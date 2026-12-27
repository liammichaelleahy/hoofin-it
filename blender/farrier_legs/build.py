"""The farrier's legs in a leather farrier's apron, holding a front hoof between the knees: version B2 of
what holds the hoof in the barn (parts.json, OK'd by Liam on Dec 14: dark brown leather, with the knife
pocket, no hands).

Run from the project folder:
    Blender -b --factory-startup --python blender/farrier_legs/build.py
Writes godot/models/farrier_legs.glb (for the game) and blender/farrier_legs/preview.png (the game's
view, front, side, three-quarter and from behind, each with a grey stand-in of the game's hoof), and
prints each part's size in cm, its triangles and the gap at every joint.

Which way it faces: the hoof's own space (hoof.gd, like horse_leg), in cm. X across the hoof, +Y toward
the toe (down the screen), +Z out of the sole toward the camera. The origin is the middle of the hoof
outline on the back of the wall (hoof.gd z = 0). The game turns glTF's Y-up back into this space.

What the photos show (ref/README.md): the farrier's hips are up past the heels, the thighs come down
either side of the hoof with their fronts toward you, and the knees are just past the toe; the hoof is
clamped between the insides of the thighs. Each leg wears its own panel of stiff leather wrapping the
front and sides, ending a hand below the knee. The two legs are separate objects (leg_r on +X, leg_l on
-X; on screen they swap, as the game turns the hoof half a turn), so the game can slide each one out to
fit a bigger hoof.
"""
import json
import math
import os
import re

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.environ.get("LEGS_OUT") or os.path.join(ROOT, "godot", "models", "farrier_legs.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
HOOF_GD = os.path.join(ROOT, "godot", "scripts", "hoof.gd")
KNIFE_GLB = os.path.join(ROOT, "godot", "models", "hoof_knife.glb")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01

UNIT_CM = 16.0
PX = 0.95 / 300.0 * UNIT_CM
WALL_Z = (0.26 + 0.016) * UNIT_CM      # the sole's face, 4.4 cm out from the back of the wall

# ---------- the sizes (parts.json, cm) ----------
# Dec 14, Liam: "the bending makes no sense" and "the legs look too big"; then "the bend still looks extreme"
# and "there isn't any crotch that they're centering into". So the farrier stands nearly straight: the
# thighs lean 12 degrees off upright and the shins 6 degrees the other way, so the knee bends only 18
# degrees (the first try was a 90-degree squat, the second 37). Upright for the farrier is UP: the sole
# faces up and forward, tipped 63 degrees (more than in a real hold), so the thighs run up the screen
# instead of swelling toward the game's close camera. The thighs close in toward the crotch, where they
# nearly touch and a jeans seat joins them.
# And the legs are slimmer than life: SIZE scales every thickness of a real leg (life()). Shrinking their
# length too made the thighs end on screen like boots, so they stay long. The grip (each panel's inside on
# the hoof wall) stays put whatever the size, so the knees move in as it shrinks.
SIZE = float(os.environ.get("LEGS_SIZE", "0.45"))
UP = Vector((0.0, -0.891, 0.454))     # the farrier's upright, in the hoof's space
FRONT = Vector((0.0, 0.454, 0.891))   # the way the farrier faces
THIGH_LEAN, SHIN_LEAN = math.radians(12), math.radians(6)
THIGH_LEN = float(os.environ.get("LEGS_THIGH", "20"))   # a real one is 44: short enough that the crotch shows at the top
SHIN_LEN = 30.0
GRIP_X = 6.6                   # the inside of each apron panel at the hoof's widest point


def life(v):
    return tuple(x * SIZE for x in v)


THIGH_KNEE = life((6.5, 6.0))     # half across, half deep, at the knee
THIGH_TOP = life((9.0, 8.0))      # and at the top
KNEE_W = life((6.5, 6.5))         # the knee itself
SHIN = life((5.5, 5.0))           # just below the knee
ANKLE_R = life((4.25, 4.0))
KNEECAP = life((3.2, 1.4))        # the bump on the front: half across, how proud
SIDES = 12                     # points round the leg
KNEE_R = 10.0 * SIZE           # how round the bend's centre line is

APRON_GAP = 0.5 * SIZE         # off the jeans
APRON_T = max(0.3, 0.8 * SIZE)         # the leather's thickness
APRON_HALF = math.radians(105)          # wraps 210 degrees: the front and both sides
STANDOFF = 0.6 * SIZE          # the stiff panel's edges stand this much further off the leg than its front
APRON_BELOW = 9.0 * SIZE       # how far the hem comes below the kneecap, along the shin
APRON_FLARE = 1.3 * SIZE       # how far the stiff hem stands off the shin
HEM_CORNER = 3.3 * SIZE
APRON_SEGS = 10                # points across the panel
FOLDS = 3                      # soft creases across the knee
FOLD_DEPTH = 0.75 * SIZE
FOLD_SPAN = 13.0 * SIZE        # the creases run this far up the thigh from the kneecap

PAD = (13.0 * SIZE, 14.0 * SIZE, max(0.2, 0.5 * SIZE))      # the knee pad: wide, tall, thick
PAD_CORNER = 4.3 * SIZE
STITCH_IN, STITCH_LEN, STITCH_EVERY, STITCH_PROUD = 1.3 * SIZE, 0.7 * SIZE, max(1.0, 1.5 * SIZE), 0.08
STRAP_W = 3.3 * SIZE           # the strap round the back of the thigh,
STRAP_UP = max(15.0, 21.0 * SIZE)       # this far above the kneecap (past the hoof's heels whatever the size)
BUCKLE = 3.8 * SIZE
POCKET = (10.0 * SIZE, 18.0 * SIZE, 1.6 * SIZE)     # the knife pocket: wide, tall, proud
POCKET_AT = (math.radians(62), 15.0 * SIZE)    # round from the front toward the outside, and above the kneecap

# the knee: its panel's inside on the hoof wall just above it (a first guess: the build slides it to fit)
KNEE = Vector((GRIP_X + THIGH_KNEE[0] + APRON_GAP + APRON_T + 0.6, 5.0, -1.5))
HIP = KNEE + (UP * math.cos(THIGH_LEAN) - FRONT * math.sin(THIGH_LEAN)) * THIGH_LEN
# the hips close in to the crotch: the two panels' insides 0.6 cm apart there
HIP.x = THIGH_TOP[0] + APRON_GAP + APRON_T + STANDOFF + 0.3
ANKLE = KNEE + (-UP * math.cos(SHIN_LEAN) - FRONT * math.sin(SHIN_LEAN)) * SHIN_LEN


# ---------- helpers ----------

def srgb(hex_):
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


def finish(bm, name, mat, smooth_deg=50, parent=None):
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
    if parent:   # the legs' roots sit at the hips (the game swings each leg from there)
        ob.parent = parent
        ob.matrix_parent_inverse = Matrix.Translation(-parent.location)
    return ob


def grid(bm, pts, closed_u=False, uv_scale=10.0):
    """Quads between rows of points (rows run along the leg, each row goes round it); uvs in cm/uv_scale"""
    vr = [[bm.verts.new(Vector(p) * CM) for p in row] for row in pts]
    uvl = bm.loops.layers.uv.verify()
    n = len(pts[0])
    along = [0.0]
    for a, b in zip(pts, pts[1:]):
        along.append(along[-1] + (Vector(a[n // 2]) - Vector(b[n // 2])).length)
    across = [0.0]
    for k in range(1, n + (1 if closed_u else 0)):
        across.append(across[-1] + (Vector(pts[len(pts) // 2][k % n]) - Vector(pts[len(pts) // 2][k - 1])).length)
    faces = []
    for i in range(len(pts) - 1):
        for k in range(n if closed_u else n - 1):
            k2 = (k + 1) % n
            f = bm.faces.new([vr[i][k], vr[i][k2], vr[i + 1][k2], vr[i + 1][k]])
            for loop, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                loop[uvl].uv = (across[kk] / uv_scale, along[ii] / uv_scale)
            faces.append(f)
    return vr, faces


def thicken(bm, t):
    """Give an open sheet a thickness t (cm) inward along its normals, with its edges closed"""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    res = bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=t * CM)
    return res


# ---------- the leg's centre line and its frames ----------

def centre_line(side):
    """Points along the leg's middle from the top of the thigh, round the knee, down the shin, each
    with its own frame: t along the leg (toward the foot), f the front of the leg, l across it.
    Returns the stations and the index of the kneecap's"""
    hip, knee, ankle = (Vector((side * v.x, v.y, v.z)) for v in (HIP, KNEE, ANKLE))
    # the thigh runs straight up past the hoof, then curves in to the crotch (a straight line from the
    # knee to the hip cut into the hoof's heels): it bends round a point halfway up, out above the knee
    mid = knee.lerp(hip, 0.5)
    mid.x = knee.x
    d1 = (knee - mid).normalized()
    d2 = (ankle - knee).normalized()
    bend = d1.angle(d2)
    # a round bend: the line leaves the thigh KNEE_R * tan(bend/2) before the knee
    cut = KNEE_R * math.tan(bend / 2)
    a, b = knee - d1 * cut, knee + d2 * cut
    lat = d1.cross(d2).normalized()
    if lat.x * side < 0:
        lat = -lat
    pts = []
    n1 = 10
    for j in range(n1):
        u = j / n1
        pts.append((1 - u) ** 2 * hip + 2 * u * (1 - u) * mid + u * u * a)
    nb = 8
    for j in range(nb + 1):
        u = j / nb
        p = (1 - u) ** 2 * a + 2 * (1 - u) * u * knee + u * u * b
        pts.append(p)
    knee_i = n1 + nb // 2
    n2 = 8
    for j in range(1, n2 + 1):
        pts.append(b.lerp(ankle, j / n2))
    stations = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        f = lat.cross(t).normalized()
        if f.z < 0 and i <= knee_i:      # the thigh's front faces the camera (+Z)
            f = -f
        if i > knee_i and f.dot(Vector((0, 1, 0))) < 0:
            f = -f
        l = t.cross(f).normalized()
        if l.x * side < 0:
            l = -l
        stations.append((p, t, f, l))
    # keep the front turning smoothly round the bend (no flips)
    for i in range(1, len(stations)):
        p, t, f, l = stations[i]
        if f.dot(stations[i - 1][2]) < 0:
            stations[i] = (p, t, -f, -l)
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + (pts[i] - pts[i - 1]).length)
    return stations, knee_i, s


def lerp2(a, b, u):
    return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)


def leg_size(i, knee_i, s):
    """half across and half deep of the jeans at station i"""
    sk = s[knee_i]
    if s[i] <= sk:
        u = s[i] / sk
        base = lerp2(THIGH_TOP, THIGH_KNEE, u ** 0.8)
        k = max(0.0, 1 - (sk - s[i]) / (10.0 * SIZE))
        return lerp2(base, KNEE_W, k * 0.6)
    u = (s[i] - sk) / (s[-1] - sk)
    near = max(0.0, 1 - (s[i] - sk) / (10.0 * SIZE))
    return lerp2(lerp2(SHIN, ANKLE_R, u), KNEE_W, near * 0.6)


def ring_point(st, a, b, q, side, bump=0.0):
    """the point at angle q round the leg (0 = the front, + toward the outside of this leg)"""
    p, t, f, l = st
    return p + f * (b + bump) * math.cos(q) + l * a * math.sin(q)


def kneecap(i, knee_i, s, q):
    ds = s[i] - s[knee_i]
    return KNEECAP[1] * math.exp(-(ds / (4.5 * SIZE)) ** 2) * math.exp(-(q / (KNEECAP[0] / KNEE_W[0])) ** 2)


# ---------- the parts ----------

def build_leg(side, mats, root):
    leather, denim, steel = mats
    sfx = "_r" if side > 0 else "_l"
    _finish = globals()["finish"]
    def finish(bm, name, mat, smooth_deg=50, parent=None):
        return _finish(bm, name + sfx, mat, smooth_deg, parent)
    stations, ki, s = centre_line(side)
    out = []

    # the leg in jeans: one tube from the top of the thigh round the knee to the ankle
    rows = []
    for i, st in enumerate(stations):
        a, b = leg_size(i, ki, s)
        rows.append([ring_point(st, a, b, 2 * math.pi * k / SIDES, side, kneecap(i, ki, s, ((2 * math.pi * k / SIDES + math.pi) % (2 * math.pi)) - math.pi))
                     for k in range(SIDES)])
    bm = bmesh.new()
    grid(bm, rows, closed_u=True)
    out.append(finish(bm, "jeans", denim, 70, root))

    # the apron panel: wraps the front and both sides, from the top down past the knee to the hem
    hem_s = s[ki] + APRON_BELOW
    last = max(i for i in range(len(s)) if s[i] <= hem_s)
    n_rows = []
    idx = list(range(0, last + 1))
    # add the exact hem row, and a few rows for the rounded corners
    sts = [(stations[i], s[i], i) for i in idx]
    p0, t0, f0, l0 = stations[last]
    u = (hem_s - s[last]) / max(1e-6, s[last + 1] - s[last])
    hem_st = (p0.lerp(stations[last + 1][0], u), t0, f0, l0)
    corner_ss = [hem_s - HEM_CORNER * (1 - math.sin(math.pi / 2 * j / 3)) for j in range(3)]
    def st_at(sv):
        for i in range(len(s) - 1):
            if s[i] <= sv <= s[i + 1]:
                w = (sv - s[i]) / (s[i + 1] - s[i])
                a, b = stations[i], stations[i + 1]
                return (a[0].lerp(b[0], w), a[1].lerp(b[1], w).normalized(), a[2].lerp(b[2], w).normalized(), a[3].lerp(b[3], w).normalized()), i + w
        return stations[-1], len(s) - 1
    sts = [(stations[i], s[i], i) for i in idx if s[i] < corner_ss[0] - 0.5]
    for sv in corner_ss + [hem_s]:
        stv, fi = st_at(sv)
        sts.append((stv, sv, fi))
    for st, sv, fi in sts:
        i0 = int(fi)
        a, b = leg_size(min(i0, len(s) - 1), ki, s)
        below = max(0.0, sv - s[ki])
        flare = APRON_FLARE * (below / APRON_BELOW) ** 1.5
        # rounded hem corners: the panel narrows over the last HEM_CORNER cm
        into = sv - (hem_s - HEM_CORNER)
        r_avg = (a + b) / 2 + APRON_GAP
        half = APRON_HALF
        if into > 0:
            half -= (HEM_CORNER - math.sqrt(max(0.0, HEM_CORNER ** 2 - into ** 2))) / r_avg
        row = []
        for k in range(APRON_SEGS + 1):
            q = -half + 2 * half * k / APRON_SEGS
            fold = 0.0
            ds = sv - s[ki]
            if -FOLD_SPAN < ds < FOLD_SPAN / 5:   # soft creases across the knee, deepest on the sides where the leather bunches
                fold = FOLD_DEPTH * math.sin(math.pi * FOLDS * (ds + FOLD_SPAN) / (FOLD_SPAN * 1.2)) * (1 - math.exp(-(q / 0.9) ** 4))
            bump = kneecap(i0, ki, s, q) + fold
            off = APRON_GAP + APRON_T + flare + STANDOFF * (abs(q) / APRON_HALF) ** 2
            row.append(ring_point(st, a + off, b + off, q, side, bump))
        n_rows.append(row)
    bm = bmesh.new()
    grid(bm, n_rows)
    thicken(bm, APRON_T)
    bm.verts.ensure_lookup_table()
    skin = BVHTree.FromBMesh(bm)

    def on_apron(st, q, lift):
        """the point on the panel's outer face at angle q round the leg at station st, lifted off it by lift cm
        (cast in from outside, so pads and pockets lie on the leather however it bends and creases)"""
        p, t, f, l = st
        d = (f * math.cos(q) + l * math.sin(q)).normalized()
        hit = skin.ray_cast((p + d * 40.0) * CM, -d)[0]
        if hit is None:
            return ring_point(st, KNEE_W[0], KNEE_W[0], q, side, lift)
        return hit / CM + d * lift
    apron = finish(bm, "apron", leather, 50, root)
    shade_apron(apron, stations, s, ki)
    out.append(apron)
    apron_rows = n_rows

    # the knee pad: a second layer of paler leather over the kneecap, rounded corners
    bm = bmesh.new()
    pad_rows = []
    nr, nc = 11, 9
    for j in range(nr):
        sv = s[ki] - PAD[1] / 2 + PAD[1] * j / (nr - 1)
        stv, fi = st_at(sv)
        a, b = leg_size(int(fi), ki, s)
        r = (a + b) / 2 + APRON_GAP + APRON_T
        edge = abs(sv - s[ki]) - (PAD[1] / 2 - PAD_CORNER)
        halfw = PAD[0] / 2 - (PAD_CORNER - math.sqrt(max(0.0, PAD_CORNER ** 2 - max(0.0, edge) ** 2)) if edge > 0 else 0.0)
        row = []
        for k in range(nc):
            x = -halfw + 2 * halfw * k / (nc - 1)
            q = x / r
            row.append(on_apron(stv, q, 0.05 + PAD[2]))
        pad_rows.append(row)
    grid(bm, pad_rows)
    thicken(bm, PAD[2] + 0.1)
    out.append(finish(bm, "knee_pad", leather, 50, root))

    # stitching: little raised dashes 1.2 in from the panel's two long edges and its hem, and round the pad
    bm = bmesh.new()
    def dash_line(points, normal_of):
        run = 0.0
        for a, b in zip(points, points[1:]):
            seg = (b - a).length
            n = int((run + seg) // STITCH_EVERY) - int(run // STITCH_EVERY)
            for m in range(n):
                at = a.lerp(b, ((int(run // STITCH_EVERY) + m + 1) * STITCH_EVERY - run) / seg)
                d = (b - a).normalized()
                nrm = normal_of(at)
                w = d.cross(nrm).normalized() * 0.09
                h = d * STITCH_LEN / 2
                ps = [at - h - w, at + h - w, at + h + w, at - h + w]
                vs = [bm.verts.new((q + nrm * STITCH_PROUD) * CM) for q in ps]
                bm.faces.new(vs)
            run += seg
    def outward(p):
        best = min(stations, key=lambda st: (st[0] - p).length)
        v = p - best[0]
        v -= best[1] * v.dot(best[1])
        return v.normalized()
    k_in = max(1, round(STITCH_IN / (2 * APRON_HALF * (KNEE_W[0] + APRON_GAP) / APRON_SEGS)))
    for k in (k_in, APRON_SEGS - k_in):
        dash_line([Vector(r[k]) for r in apron_rows[:-2]], outward)
    hem = apron_rows[-2]
    dash_line([Vector(p) for p in hem[k_in:APRON_SEGS - k_in + 1]], outward)
    ring = [Vector(p) for p in pad_rows[1][1:-1]] + [Vector(r[-2]) for r in pad_rows[1:-1]] + \
           [Vector(p) for p in reversed(pad_rows[-2][1:-1])] + [Vector(r[1]) for r in reversed(pad_rows[1:-1])]
    dash_line([p + outward(p) * (PAD[2] + 0.1) for p in ring + ring[:1]], outward)
    out.append(finish(bm, "stitching", leather, 80, root))

    # the strap round the back of the thigh, between the panel's two side edges, buckled on the outside
    stv, fi = st_at(s[ki] - STRAP_UP)
    a, b = leg_size(int(fi), ki, s)
    bm = bmesh.new()
    rows = []
    for w in (-STRAP_W / 2, STRAP_W / 2):
        stw, _ = st_at(s[ki] - STRAP_UP + w)
        n = 10
        row = []
        for k in range(n + 1):
            end = 1 - min(k, n - k) / 2.0          # 1 at the two ends, tucked under the panel's edges
            r = 0.85 + max(0.0, end) * (APRON_GAP + STANDOFF * 0.85)
            row.append(ring_point(stw, a + r, b + r, APRON_HALF - 0.12 + (2 * math.pi - 2 * APRON_HALF + 0.24) * k / n, side))
        rows.append(row)
    grid(bm, rows)
    thicken(bm, 0.35)
    out.append(finish(bm, "thigh_strap", leather, 50, root))
    bm = bmesh.new()
    p, t, f, l = stv
    q = APRON_HALF + 0.12
    c = ring_point(stv, a + 1.0 + 0.5 * STANDOFF, b + 1.0 + 0.5 * STANDOFF, q, side)
    nrm = (c - p - t * (c - p).dot(t)).normalized()
    tang = t.cross(nrm).normalized()
    bw, bt = BUCKLE / 2, 0.35
    for (x0, x1, y0, y1) in ((-bw, bw, bw - 0.5, bw), (-bw, bw, -bw, -bw + 0.5), (-bw, -bw + 0.5, -bw, bw), (bw - 0.5, bw, -bw, bw)):
        res = bmesh.ops.create_cube(bm, size=1.0)
        for v in res["verts"]:
            lx = (x0 + x1) / 2 + v.co.x * (x1 - x0)
            ly = (y0 + y1) / 2 + v.co.y * (y1 - y0)
            lz = v.co.z * bt
            v.co = (c + tang * lx + t * ly + nrm * lz) * CM
    out.append(finish(bm, "buckle", steel, 30, root))

    pocket = None
    if side < 0:
        # the knife pocket on the outside-front of this leg, stitched on, open at the top
        q0, up = POCKET_AT
        bm = bmesh.new()
        rows = []
        nr, nc = 6, 6
        for j in range(nr):
            sv = s[ki] - up - POCKET[1] / 2 + POCKET[1] * j / (nr - 1)
            stv, fi = st_at(sv)
            a, b = leg_size(int(fi), ki, s)
            r = (a + b) / 2 + APRON_GAP + APRON_T
            bulge = POCKET[2] * math.sin(math.pi * (0.15 + 0.7 * j / (nr - 1)))
            row = []
            for k in range(nc):
                x = -POCKET[0] / 2 + POCKET[0] * k / (nc - 1)
                edge = 1 - (2 * k / (nc - 1) - 1) ** 2
                row.append(on_apron(stv, q0 + x / r, 0.1 + bulge * edge))
            rows.append(row)
        grid(bm, rows)
        thicken(bm, 0.4)
        pocket = finish(bm, "knife_pocket", leather, 50, root)
        out.append(pocket)
        # where the game puts the hoof knife: in the pocket's mouth, handle up the leg toward the hip
        stv, fi = st_at(s[ki] - up - POCKET[1] / 2 + 1.0)
        a, b = leg_size(int(fi), ki, s)
        mouth = on_apron(stv, q0, 0.9)
        sock = bpy.data.objects.new("knife_socket" + sfx, None)
        bpy.context.collection.objects.link(sock)
        sock.parent = root
        p, t, f, l = stv
        handle = -t                                   # handle up the leg, out of the pocket
        face = (mouth - p - t * (mouth - p).dot(t)).normalized()
        x = handle.cross(face).normalized()
        # the knife shrinks with the legs (it is the game's real-size knife, which matched legs of 0.8)
        sock.matrix_world = Matrix.Translation((mouth + t * 5.0 * SIZE / 0.8) * CM) @ Matrix((x, handle, face)).transposed().to_4x4() \
            @ Matrix.Scale(min(1.0, SIZE / 0.8), 4)
    return out


def shade_apron(ob, stations, s, ki):
    """Paint shading into the panel's vertex colours (the game multiplies its leather texture by them,
    from the critic): the leather rolls into shadow over the outer quarter of its wrap on both sides, so
    the thigh reads as round, and the creases across the knee are darker in their grooves"""
    me = ob.data
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        x = v.co / CM
        i = min(range(len(stations)), key=lambda j: (stations[j][0] - x).length)
        p, t, f, l = stations[i]
        d = x - p
        q = math.atan2(d.dot(l), d.dot(f))
        u = min(1.0, abs(q) / APRON_HALF)
        k = max(0.0, (u - 0.75) / 0.25)
        k = k * k * (3 - 2 * k)
        shade = 1.0 - 0.45 * k
        ds = s[i] + d.dot(t) - s[ki]
        if -FOLD_SPAN < ds < FOLD_SPAN / 5:
            groove = -math.sin(math.pi * FOLDS * (ds + FOLD_SPAN) / (FOLD_SPAN * 1.2)) * (1 - math.exp(-(q / 0.9) ** 4))
            shade *= 1.0 - 0.3 * max(0.0, groove)
        col.data[v.index].color = (shade, shade, shade, 1.0)
    me.color_attributes.active_color = col


def build():
    leather = material("leather", "#553521", 0.8)
    denim = material("denim", "#4a5a78", 0.95)
    steel = material("steel", "#9aa0a6", 0.32, 0.35)
    parts = []
    for side, name in ((1, "leg_r"), (-1, "leg_l")):
        root = bpy.data.objects.new(name, None)
        bpy.context.collection.objects.link(root)
        root.location = Vector((side * HIP.x, HIP.y, HIP.z)) * CM
        bpy.context.view_layer.update()
        parts += build_leg(side, (leather, denim, steel), root)
        # where the panel grips the hoof's widest point: the game swings the leg from the hip to move it
        grip = bpy.data.objects.new("grip_" + name[-1], None)
        bpy.context.collection.objects.link(grip)
        grip.parent = root
        grip.matrix_world = Matrix.Translation(Vector((side * GRIP_X, 0.0, 2.2)) * CM)
    parts.append(build_seat(denim))
    return parts


def build_seat(denim):
    """the seat of the jeans, joining the tops of the two thighs at the crotch (seat_c: the game keeps it
    still while the legs swing from the hips)"""
    et = (HIP - KNEE); et.x = 0; et.normalize()      # up the thigh
    ex = Vector((1, 0, 0))
    ef = ex.cross(et).normalized()
    if ef.z < 0:
        ef = -ef
    c = Vector((0, HIP.y, HIP.z)) + et * THIGH_TOP[0] * 0.3
    ax, at, af = HIP.x + THIGH_TOP[0] * 1.15, THIGH_TOP[0] * 1.2, THIGH_TOP[1] * 1.3
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
    for v in bm.verts:
        x, y, zz = v.co
        v.co = (c + ex * x * ax + et * y * at + ef * zz * af) * CM
    return finish(bm, "seat_c", denim, 60)


# ---------- the game's hoof outline (as horse_leg) ----------

def hoof_outline(steps=24):
    src = open(HOOF_GD, encoding="utf-8").read()
    body = re.search(r"const OUTER := (\[.*?\])\n", src).group(1)
    cmds = json.loads(body)
    pts, cur = [], None
    for c in cmds:
        if c[0] == "M":
            cur = Vector((c[1], c[2])); pts.append(cur)
        elif c[0] == "L":
            e = Vector((c[1], c[2]))
            pts += [cur.lerp(e, s / steps) for s in range(1, steps + 1)]; cur = e
        else:
            a, b, e = Vector((c[1], c[2])), Vector((c[3], c[4])), Vector((c[5], c[6]))
            for s in range(1, steps + 1):
                t = s / steps
                pts.append((1 - t) ** 3 * cur + 3 * (1 - t) ** 2 * t * a + 3 * (1 - t) * t * t * b + t ** 3 * e)
            cur = e
    pts.pop()
    return [Vector(((p.x - 150) * PX, -(p.y - 150) * PX)) for p in pts]


# ---------- checks ----------

def world_verts(ob):
    return [ob.matrix_world @ v.co for v in ob.data.vertices]


def tree(ob):
    vs = world_verts(ob)
    return BVHTree.FromPolygons(vs, [p.vertices[:] for p in ob.data.polygons]), vs


def gap(a, b):
    ta, va = tree(a)
    tb, vb = tree(b)
    if ta.overlap(tb):
        return 0.0
    return min(min(tb.find_nearest(x)[3] for x in va), min(ta.find_nearest(x)[3] for x in vb)) / CM


ATTACH = [("knee_pad", "apron"), ("stitching", "apron"), ("thigh_strap", "apron"), ("buckle", "thigh_strap"),
          ("knife_pocket", "apron")]


def report(parts, outline):
    tris = 0
    print("PARTS          size X x Y x Z, cm; triangles")
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for ob in parts:
        vs = world_verts(ob)
        a = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        b = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        lo = Vector(map(min, lo, a)); hi = Vector(map(max, hi, b))
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += t
        sz = (b - a) / CM
        print(f"  {ob.name:14s} {sz.x:5.1f} x {sz.y:5.1f} x {sz.z:5.1f}   {t:5d}")
    used = {m.name for ob in parts for m in ob.data.materials}
    print(f"TRIANGLES {tris} of {PARTS['budget']['triangles']}   MATERIALS {len(used)} {sorted(used)}")
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS         part -> attaches to: gap cm (must be 0)")
    for a, b in ATTACH:
        for sfx in ("_r", "_l"):
            if a + sfx not in by:
                continue
            g = gap(by[a + sfx], by[b + sfx])
            ok &= g < 0.1
            print(f"  {a + sfx:14s} -> {b + sfx:14s} gap {g:6.3f}  {'OK' if g < 0.1 else 'FIX'}")
    for b in ("jeans_r", "jeans_l"):      # the seat joins both thighs
        g = gap(by["seat_c"], by[b])
        ok &= g < 0.1
        print(f"  {'seat_c':14s} -> {b:14s} gap {g:6.3f}  {'OK' if g < 0.1 else 'FIX'}")
    # nothing in front of the sole: no point of the legs inside the hoof's outline, above the wall's back
    poly = outline
    def inside(x, y):
        c = False
        for p, q in zip(poly, poly[1:] + poly[:1]):
            if (p.y > y) != (q.y > y) and x < (q.x - p.x) * (y - p.y) / (q.y - p.y) + p.x:
                c = not c
        return c
    bad = 0
    for ob in parts:
        for v in world_verts(ob):
            v = v / CM
            if v.z > 0 and inside(v.x, v.y):
                bad += 1
                if bad <= 4:
                    print(f"    over the sole: {ob.name} at {v.x:.1f}, {v.y:.1f}, {v.z:.1f}")
    print(f"  over the sole: {bad} points  {'OK' if bad == 0 else 'FIX'}")
    ok &= bad == 0
    # how close the panels come to the hoof's sides (the grip)
    # cast sideways from the middle of the hoof, at the wall's mid depth, along its widest few cm
    wall = max(p.x for p in outline)
    near = {}
    for ob in parts:
        if ob.name.startswith("apron"):
            t, _ = tree(ob)
            sx = 1 if ob.name.endswith("_r") else -1
            hits = []
            for y in (-3.0, -1.5, 0.0, 1.5, 3.0):
                for z in (0.5, 2.2, 4.0):
                    h = t.ray_cast(Vector((0, y, z)) * CM, Vector((sx, 0, 0)))[0]
                    if h is not None:
                        hits.append(abs(h.x) / CM - wall)
            near[ob.name] = min(hits) if hits else None
    print("  grip: the panels' inside to the hoof wall (want 0 to 0.5):",
          {k: (round(v, 2) if v is not None else None) for k, v in near.items()})
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")
    return lo / CM, hi / CM


# ---------- preview ----------

def standin(outline):
    bm = bmesh.new()
    vs0 = [bm.verts.new(Vector((p.x, p.y, 0.0)) * CM) for p in outline]
    vs1 = [bm.verts.new(Vector((p.x, p.y, WALL_Z)) * CM) for p in outline]
    n = len(outline)
    for k in range(n):
        bm.faces.new([vs0[k], vs0[(k + 1) % n], vs1[(k + 1) % n], vs1[k]])
    bm.faces.new(vs1)
    return finish(bm, "standin", material("standin", "#8a7a66", 0.9), 30)


def standin_leg():
    """the horse's pastern and cannon going back between the thighs, preview only"""
    bm = bmesh.new()
    rows = []
    for j in range(8):
        u = j / 7
        c = Vector((0, -5.0 - 32 * u, -3.0 - 20 * u))
        rows.append([c + Vector((4.4 * math.cos(q), 0, 3.6 * math.sin(q))) for q in (2 * math.pi * k / 12 for k in range(12))])
    grid(bm, rows, closed_u=True)
    return finish(bm, "standin_leg", material("standin_coat", "#8b5a33", 0.95), 60)


def knife_standin():
    """the game's hoof knife in the pocket, preview only"""
    sock = bpy.data.objects.get("knife_socket_l")
    if not sock or not os.path.exists(KNIFE_GLB):
        return []
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=KNIFE_GLB)
    new = [o for o in bpy.data.objects if o not in before]
    holder = bpy.data.objects.new("knife_preview", None)
    bpy.context.collection.objects.link(holder)
    for o in new:
        if o.parent is None:
            o.parent = holder
    # glTF's Y-up came in as Blender Z-up already; the knife's handle runs along its +Y
    holder.matrix_world = sock.matrix_world
    return new + [holder]


def render(lo, hi, outline):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    for rot, energy in (((40, 20, 30), 3.0), ((-120, 0, -30), 1.2)):
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.data.use_shadow = False
        sun.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(sun)
    # preview colours the game gives by part name: the paler pad, cream stitches
    pale = material("leather_pale", "#86603c", 0.85)
    cream = material("stitch", "#e6d2a8", 0.9)
    swaps = []
    for ob in bpy.data.objects:
        if ob.type == "MESH" and ob.name.startswith(("knee_pad", "knife_pocket")):
            swaps.append((ob, ob.data.materials[0])); ob.data.materials[0] = pale
        if ob.type == "MESH" and ob.name.startswith("stitching"):
            swaps.append((ob, ob.data.materials[0])); ob.data.materials[0] = cream
    extra = [standin(outline), standin_leg()] + knife_standin()

    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    W, H = 704, 396

    def shoot(name, pos, look, up, ortho=None, persp_fov=None):
        cam.data.type = "ORTHO" if ortho else "PERSP"
        if ortho:
            cam.data.ortho_scale = ortho * CM
        else:
            cam.data.sensor_fit = "VERTICAL"
            cam.data.angle = math.radians(persp_fov)
        cam.data.clip_start = 0.01
        cam.data.clip_end = 20
        zc = (pos - look).normalized()
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        cam.matrix_world = Matrix.Translation(pos * CM) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        scene.render.resolution_x, scene.render.resolution_y = W, H
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        return np.array(img.pixels[:]).reshape(H, W, 4)

    # the game's own camera, worked out from barn.gd (_place_camera, cam_look) and holder.gd REST_ROT
    game_pos = Vector((-4.4, -8.06, 29.86))
    game_look = Vector((0.6, 1.3, 1.6))
    game_up = Vector((0.026, -0.976, -0.217))
    MID = Vector((0.0, -4.0, -8.0))       # about the middle of the legs, for the upright views
    tiles = [
        shoot("game", game_pos, game_look, game_up, persp_fov=40),
        shoot("wide", game_pos * 2.6, game_look, game_up, persp_fov=40),
        shoot("front", MID + FRONT * 200, MID, UP, ortho=85),
        shoot("side", MID + Vector((200, 0, 0)), MID, UP, ortho=85),
        shoot("threeq", Vector((90, 40, 90)), Vector((0, -5, -5)), Vector((0, -1, 0)).cross(Vector((1, 0, 0))).cross(Vector((1, 0, 0))) * -1, persp_fov=40),
        shoot("back", MID - FRONT * 150 + UP * 30, MID, UP, persp_fov=40),
    ]
    rows = [np.concatenate(tiles[0:2], 1), np.concatenate(tiles[2:4], 1), np.concatenate(tiles[4:6], 1)]
    sheet = np.concatenate(list(reversed(rows)), 0)
    out = bpy.data.images.new("preview", sheet.shape[1], sheet.shape[0])
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    for ob, m in swaps:
        ob.data.materials[0] = m
    for ob in extra:
        bpy.data.objects.remove(ob)
    print("PREVIEW", OUT_PNG, "(rows: the game's view and pulled back; front and side; three-quarter and from behind)")


def export():
    for ob in bpy.data.objects:
        ob.select_set(ob.name.startswith(("leg_", "jeans", "apron", "knee_pad", "stitching", "thigh_strap",
                                          "buckle", "knife_pocket", "knife_socket", "grip_", "seat")))
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True,
                              export_vertex_color="ACTIVE")
    print("EXPORTED", OUT_GLB)


def grip(parts, outline):
    """the closest the right panel's inside comes to the hoof wall, cm (negative: it cuts into the hoof)"""
    wall = max(p.x for p in outline)
    t, _ = tree(next(ob for ob in parts if ob.name == "apron_r"))
    hits = [t.ray_cast(Vector((0, y, zz)) * CM, Vector((1, 0, 0)))[0] for y in (-3.0, -1.5, 0.0, 1.5, 3.0)
            for zz in (0.5, 2.2, 4.0)]
    return min(h.x / CM - wall for h in hits if h is not None)


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    for coll in (bpy.data.meshes, bpy.data.materials):
        for d in list(coll):
            coll.remove(d)


outline = hoof_outline()
# build, then slide the legs sideways until the panels just touch the hoof wall (0.1 cm off it) and build
# again: the knee's place in the sizes above is only a first guess
for attempt in range(3):
    clear()
    parts = build()
    bpy.context.view_layer.update()
    g = grip(parts, outline)
    if abs(g - 0.1) < 0.05:
        break
    for v in (KNEE, ANKLE):
        v.x += 0.1 - g
print(f"KNEE X {KNEE.x:.2f} (size {SIZE})")
if __name__ == "__main__":          # painted.py borrows the finished shapes
    lo, hi = report(parts, outline)
    export()
    render(lo, hi, outline)
