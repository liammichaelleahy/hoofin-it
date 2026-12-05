"""Horse lower leg for Hoofin' It: hairline, heel bulbs, the leg (pastern, fetlock and cannon in one tube), ergot and the
Clydesdale's feathers (parts.json, OK'd by Liam on Dec 4).

Run from the project folder:
    Blender -b --factory-startup --python blender/horse_leg/build.py
Writes godot/models/horse_leg.glb (for the game) and blender/horse_leg/preview.png (the game's view,
the sole view, side, back and three-quarter, each with a grey stand-in of the game's hoof), and
prints each part's size in cm, its triangles and the gap at every joint.

Which way it faces: the hoof's own space (hoof.gd), in cm. X across the hoof, +Y toward the toe,
+Z out of the sole toward the camera. The origin is the middle of the hoof outline on the plane
where the wall meets the hairline (hoof.gd's z = 0, the back of the wall; the wall runs from there
to Z 4.4, the sole's face). The heels are at -Y, and the leg leaves from there going -Y and -Z.
The game turns glTF's Y-up back into this space (hoof.gd).

The hoof outline is read from hoof.gd (OUTER), so the hairline follows the wall exactly.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "horse_leg.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
HOOF_GD = os.path.join(ROOT, "godot", "scripts", "hoof.gd")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01                      # sizes are in cm, Blender works in metres

# the game's hoof: 0.95 units across its 300-pixel drawing space, 1 unit = 16 cm (parts.json anchor)
UNIT_CM = 16.0
PX = 0.95 / 300.0 * UNIT_CM    # cm per drawing pixel
WALL_Z = (0.26 + 0.016) * UNIT_CM   # hoof.gd DEPTH + BEVEL_T: the sole's face, 4.4 cm out

# ---------- the sizes (parts.json, cm) ----------
# Round 3 follows the fresh critic: the pastern starts at the heels (it showed a fetlock right above
# them), the bulbs are low merged pads, the fetlock is part of one smooth leg tube, the hairline
# tucks inside the wall except at the heels, and the feathers are fewer, broader, drooping locks.
SIDES = 20                     # points round the leg
HAIR_R, HAIR_Z = 0.45, -0.15   # the hairline roll: radius, how far back
HAIR_OUT_HEELS, HAIR_OUT_TOE = 0.05, -0.3      # how far its middle sits outside the wall: over the back 3 cm, and from the quarters to the toe (tucked in)
HAIR_SAMPLES, HAIR_SIDES = 56, 8
BULB_R = (2.5, 1.6, 1.25)      # each heel bulb: 5.0 wide, 3.2 along the leg, 2.5 deep (critic)
BULB_X, BULB_Y, BULB_Z = 2.1, -4.9, -0.2       # 0.8 overlap between them: 9.2 across together
PASTERN_TILT = 40.0            # degrees back from the sole's plane
FETLOCK_BEND = 35.0            # the cannon turns this much more toward the sole's plane
PASTERN_LEN = 10.5             # from the heels to the fetlock's middle
FETLOCK_W, FETLOCK_D, FETLOCK_BACK = 9.0, 8.5, 1.5    # the joint, and how far its bulge sits toward the back
CANNON_LEN, CANNON_W, CANNON_D = 30.0, 8.5, 7.0
ERGOT_LEN, ERGOT_W, ERGOT_H = 2.5, 2.0, 0.6
FEATHER_LOCKS, FEATHER_ROOT_W, FEATHER_TIP_W, FEATHER_DROOP = 10, 3.0, 0.5, 30.0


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


def finish(bm, name, mat, smooth_deg=70):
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


def loft(bm, rings, uv=None, cap_start=False, cap_end=False):
    """Join rings of points (cm, all the same length) with quads, with uvs running round (u) and
    along (v, in cm / 10) so the game's hair texture lies along the leg"""
    vr = [[bm.verts.new(Vector(p) * CM) for p in r] for r in rings]
    uvl = bm.loops.layers.uv.verify()
    along = [0.0]
    for a, b in zip(rings, rings[1:]):
        ca = sum((Vector(p) for p in a), Vector()) / len(a)
        cb = sum((Vector(p) for p in b), Vector()) / len(b)
        along.append(along[-1] + (cb - ca).length)
    n = len(rings[0])
    for i, (a, b) in enumerate(zip(vr, vr[1:])):
        for k in range(n):
            f = bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
            for loop, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                loop[uvl].uv = (kk / n * 2.0, along[ii] / 10.0)
    if cap_start:
        bm.faces.new(list(reversed(vr[0])))
    if cap_end:
        bm.faces.new(vr[-1])
    return vr


def ellipse(c, t, a, b, sides=SIDES):
    """A ring round centre c (cm) across the leg's direction t: a half across (X), b half deep.
    Angle 0 is +X and 90 degrees is the leg's front (the toe side), like the hoof outline's rings."""
    t = Vector(t).normalized()
    w = Vector((1, 0, 0)).cross(t).normalized()       # the front of the leg, toward the toe
    return [tuple(Vector(c) + a * math.cos(q) * Vector((1, 0, 0)) + b * math.sin(q) * w)
            for q in (2 * math.pi * k / sides for k in range(sides))]


def ellipsoid(bm, c, r, segs=16, rings=10, axes=None):
    axes = axes or (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
    pts = []
    for j in range(1, rings):
        ph = math.pi * j / rings
        pts.append([tuple(Vector(c) + r[0] * math.sin(ph) * math.cos(q) * axes[0] + r[1] * math.sin(ph) * math.sin(q) * axes[1]
                          + r[2] * math.cos(ph) * axes[2]) for q in (2 * math.pi * k / segs for k in range(segs))])
    vr = loft(bm, pts)
    top = bm.verts.new((Vector(c) + r[2] * axes[2]) * CM)
    bot = bm.verts.new((Vector(c) - r[2] * axes[2]) * CM)
    for k in range(segs):
        bm.faces.new([vr[0][(k + 1) % segs], vr[0][k], top])
        bm.faces.new([vr[-1][k], vr[-1][(k + 1) % segs], bot])


# ---------- the game's hoof outline ----------

def hoof_outline(steps=24):
    """hoof.gd's OUTER outline, in cm in the hoof's space (toe at +Y)"""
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


def hull(pts):
    """Convex hull (the outline with the notch between the heels bridged)"""
    ps = sorted(set((round(p.x, 5), round(p.y, 5)) for p in pts))

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in ps:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(ps):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return [Vector(p) for p in lower[:-1] + upper[:-1]]


def polar(poly, n, grow=0.0, centre=Vector((0, 0))):
    """n points round a convex outline, at even angles from centre (angle 0 = +X, 90 = toe),
    each pushed out by grow cm"""
    out = []
    for k in range(n):
        q = 2 * math.pi * k / n
        d = Vector((math.cos(q), math.sin(q)))
        best = None
        for a, b in zip(poly, poly[1:] + poly[:1]):
            e = b - a
            den = d.x * (-e.y) - d.y * (-e.x)
            if abs(den) < 1e-9:
                continue
            r = a - centre
            t = (r.x * (-e.y) - r.y * (-e.x)) / den
            s = (d.x * r.y - d.y * r.x) / den
            if t > 0 and 0 <= s <= 1 and (best is None or t < best):
                best = t
        out.append(centre + d * (best + grow))
    return out


def resample(poly, n):
    """n points evenly spaced along a closed outline"""
    seg = [(a - b).length for a, b in zip(poly, poly[1:] + poly[:1])]
    total, out, k, run = sum(seg), [], 0, 0.0
    for i in range(n):
        want = total * i / n
        while run + seg[k] < want:
            run += seg[k]; k += 1
        a, b = poly[k], poly[(k + 1) % len(poly)]
        out.append(a.lerp(b, (want - run) / seg[k]))
    return out


# ---------- the parts ----------

def build():
    coat = material("coat", "#ffffff", 0.95)
    skin = material("bulb_skin", "#5a4a40", 0.8)
    feather = material("feather_hair", "#e8e2d6", 0.95)
    outline = hoof_outline()
    hl = hull(outline)
    heel_y = min(p.y for p in outline)
    parts = []

    # the leg's centre line: from the heels up the pastern at PASTERN_TILT, through the fetlock,
    # then the cannon, bent FETLOCK_BEND further toward the sole's plane
    tp = math.radians(PASTERN_TILT)
    d1 = Vector((0, -math.cos(tp), -math.sin(tp)))
    tc = math.radians(PASTERN_TILT - FETLOCK_BEND)
    d2 = Vector((0, -math.cos(tc), -math.sin(tc)))
    dm = (d1 + d2).normalized()
    s0 = Vector((0, -4.2, -2.4))                # the pastern proper starts here, just behind the heels
    fet = s0 + d1 * PASTERN_LEN                 # the fetlock's middle
    w1 = Vector((1, 0, 0)).cross(d1).normalized()      # the leg's front (toe side); -w1 is its back
    wm = Vector((1, 0, 0)).cross(dm).normalized()
    w2 = Vector((1, 0, 0)).cross(d2).normalized()

    # one smooth tube: the hoof's outline just behind the wall, the pastern, the fetlock (its bulge
    # toward the back) and the cannon, open at its far end off the top of the screen
    rings = [
        [(p.x, p.y, -0.3) for p in polar(hl, SIDES, 0.15)],
        [(p.x, p.y, -1.4) for p in polar([q * 0.9 for q in hl], SIDES, 0.0, Vector((0, -1.0)))],
        ellipse(s0, d1, 4.6, 3.5),
        ellipse(s0 + d1 * 4.0, d1, 4.2, 3.3),
        ellipse(s0 + d1 * 7.5, d1, 4.0, 3.2),
        ellipse(fet - w1 * 0.4 - d1 * 1.0, d1, 4.3, 3.8),
        ellipse(fet - wm * FETLOCK_BACK * 0.5, dm, FETLOCK_W / 2, FETLOCK_D / 2),
        ellipse(fet + d2 * 1.6 - w2 * 0.4, d2, 4.4, 3.8),
        ellipse(fet + d2 * 4.0, d2, CANNON_W / 2, CANNON_D / 2),
        ellipse(fet + d2 * 16.0, d2, CANNON_W / 2 * 0.97, CANNON_D / 2 * 0.97),
        ellipse(fet + d2 * CANNON_LEN, d2, CANNON_W / 2 * 0.94, CANNON_D / 2 * 0.94),
    ]
    bm = bmesh.new()
    loft(bm, rings, cap_start=True)
    parts.append(finish(bm, "leg", coat))

    # hairline: a soft roll hugging the wall's outline, just over its back edge at the heels and
    # tucked inside it from the quarters round to the toe, where a real wall hides it
    ring = resample(hull(outline), HAIR_SAMPLES)
    rings = []
    for i, p in enumerate(ring):
        tg = (ring[(i + 1) % len(ring)] - ring[i - 1]).normalized()
        out = Vector((tg.y, -tg.x))
        if out.dot(p) < 0:
            out = -out
        k = min(1.0, max(0.0, (p.y - (heel_y + 3.0)) / 2.0))       # 0 over the back 3 cm, 1 from 2 cm further on
        off = HAIR_OUT_HEELS + (HAIR_OUT_TOE - HAIR_OUT_HEELS) * k
        o3 = Vector((out.x, out.y, 0))
        c = Vector((p.x, p.y, HAIR_Z)) + o3 * off
        rings.append([tuple(c + HAIR_R * (math.cos(q) * o3 + math.sin(q) * Vector((0, 0, 1))))
                      for q in (2 * math.pi * k2 / HAIR_SIDES for k2 in range(HAIR_SIDES))])
    bm = bmesh.new()
    loft(bm, rings + rings[:1])
    parts.append(finish(bm, "hairline", coat))

    # heel bulbs: two low pads, merged, filling the notch between the heels
    bm = bmesh.new()
    for s in (1, -1):
        ellipsoid(bm, (s * BULB_X, BULB_Y, BULB_Z), BULB_R)
    parts.append(finish(bm, "heel_bulbs", skin))

    # ergot: a flat tuft lying on the back of the fetlock, pointing down the leg toward the heels
    bm = bmesh.new()
    back = fet - w1 * (FETLOCK_D / 2 + FETLOCK_BACK * 0.5 - 0.35)
    tip = back - d1 * ERGOT_LEN + w1 * 0.3
    loft(bm, [ellipse(back, d1, ERGOT_W / 2, ERGOT_H / 2, 8), ellipse(back.lerp(tip, 0.6), d1, ERGOT_W / 2 * 0.7, ERGOT_H / 2 * 0.7, 8)],
         cap_start=True)
    vr_tip = bm.verts.new(tip * CM)
    last = list(bm.verts)[8:16]
    for k in range(8):
        bm.faces.new([last[k], last[(k + 1) % 8], vr_tip])
    parts.append(finish(bm, "ergot", coat))

    # feathers (the Clydesdale): broad locks from round the back and sides of the pastern, drooping
    # outward over the heel bulbs, their tips stopping just past the hairline
    bm = bmesh.new()
    root_c = s0 + d1 * 7.0
    for i in range(FEATHER_LOCKS):
        q = math.radians(195 + 150 * i / (FEATHER_LOCKS - 1))          # round the back half (the heel side)
        rad = (math.cos(q) * Vector((1, 0, 0)) + math.sin(q) * w1).normalized()
        start = root_c + Vector((math.cos(q) * 3.9, 0, 0)) + math.sin(q) * w1 * 3.0
        length = (0.5 - start.z) / -d1.z                                # down the leg to just past the hairline
        end = start - d1 * length + rad * length * math.tan(math.radians(FEATHER_DROOP)) * 0.5
        end.z = min(end.z, 0.5)
        mid = start.lerp(end, 0.5) + rad * 1.0
        path = [(1 - t) ** 2 * start + 2 * (1 - t) * t * mid + t * t * end for t in (j / 5 for j in range(6))]
        rings = []
        for j, p in enumerate(path):
            a = (path[min(j + 1, 5)] - path[max(j - 1, 0)]).normalized()
            side = a.cross(rad).normalized()
            wdt = (FEATHER_ROOT_W + (FEATHER_TIP_W - FEATHER_ROOT_W) * j / 5) / 2
            rings.append([tuple(p + wdt * math.cos(k * 2 * math.pi / 6) * side + 0.18 * math.sin(k * 2 * math.pi / 6) * rad)
                          for k in range(6)])
        loft(bm, rings, cap_start=True, cap_end=True)
    parts.append(finish(bm, "feathers", feather))

    # the new feathers (feathers_next in parts.json, OK'd by Liam on Dec 5, from his photos ref/clyde_*):
    # held up, the long hair falls with gravity (down the screen, toward the toe), in a curtain down
    # each side of the hoof past the toe, and a short fringe droops over the heels. Flat tapered locks
    # facing the camera, never over the sole. Built beside the old feathers until Liam picks
    parts.append(finish(curtains_and_fringe(outline, s0, d1, w1), "feathers_new", feather, smooth_deg=80))
    parts.append(finish(curtains_and_fringe(outline, s0, d1, w1, lite=True), "feathers_lite", feather, smooth_deg=80))
    return parts, outline


def ribbon(bm, path, w0, w1_, face=Vector((0, 0, 1))):
    """A flat tapered lock along path (cm points), w0 wide at the root narrowing to w1_, lying across
    face (so it faces the camera); three points across with a slight crease so it catches the light"""
    rings = []
    n = len(path)
    for j, p in enumerate(path):
        a = (path[min(j + 1, n - 1)] - path[max(j - 1, 0)]).normalized()
        side = a.cross(face).normalized()
        half = (w0 + (w1_ - w0) * j / (n - 1)) / 2
        rings.append([tuple(p - side * half), tuple(p + face * 0.12 * half), tuple(p + side * half)])
    vr = [[bm.verts.new(Vector(q) * CM) for q in r] for r in rings]
    uvl = bm.loops.layers.uv.verify()
    for i in range(n - 1):
        for k in range(2):
            f = bm.faces.new([vr[i][k], vr[i][k + 1], vr[i + 1][k + 1], vr[i + 1][k]])
            for loop, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                loop[uvl].uv = (kk / 2, ii / (n - 1))


def bez(p0, p1, p2, p3, n):
    return [(1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3
            for t in (j / (n - 1) for j in range(n))]


CURTAIN_LOCKS = 30            # each side, in two overlapping layers
CURTAIN_LOCKS_LITE = 14       # the lighter version's
RIGHT_IN = 0.45               # the full version's on-screen right curtain hangs this share as far out
SKIRT_LOCKS = 10              # behind the hoof, showing below the toe between the curtains
PASTERN_LOCKS = 8             # lying over the back of the pastern (the side facing the camera)
FRINGE_LOCKS = 14             # flopping over the heels' edge


def curtains_and_fringe(outline, s0, d1, w1, lite=False):
    """Round 3 follows the fresh critic: wider overlapping locks so the curtains read as a mass, a
    skirt below the toe, hair over the back of the pastern, a fringe that shows over the heel edge,
    and ends that hang straight with a ragged hem instead of flaring like a broom.
    Both sides mirror each other (Liam found them lopsided, Dec 5). lite (Liam, Dec 5: "a bit much"):
    thinner curtains staying closer to the hoof, and no hair over the pastern"""
    bm = bmesh.new()
    half_w = max(p.x for p in outline)                  # the wall's half width, about 6.1
    toe_y = max(p.y for p in outline)
    heel_y = min(p.y for p in outline)
    rnd = np.random.default_rng(7)

    def wavy(path, side, wave, ph):
        n = len(path) - 1
        return [q + Vector((side * wave * math.sin(ph + 2.2 * math.pi * j / n) * min(1, j / 3), 0, 0)) for j, q in enumerate(path)]

    locks = CURTAIN_LOCKS_LITE if lite else CURTAIN_LOCKS
    spread = 0.9 if lite else 3.0                       # how far out past the wall the highest locks hang
    for i in range(locks):
        u = (i // 2) / (locks // 2 - 1)                 # spread evenly up the leg; the front layer sits half a lock over
        u = min(1.0, max(0.0, u + (0.5 / (locks // 2) if i % 2 else 0.0) + rnd.uniform(-0.02, 0.02)))
        t_up = 0.5 + 8.5 * u
        rx, rb = rnd.uniform(3.6, 4.4), rnd.uniform(-1.0, 1.5)
        # the light curtains hang level with the wall (Z 1.8 to 3.2), so the game's slight turn of the hoof
        # doesn't push one side out further than the other on screen (Liam: lopsided)
        zl = ((1.8 if i % 2 == 0 else 3.2) if lite else (-1.5 if i % 2 == 0 else 0.5)) + rnd.uniform(-0.3, 0.3)
        x_out = half_w + 0.3 + spread * u ** 0.7        # higher roots hang further out
        end_y = toe_y + rnd.uniform(1.0, 7.0) - 1.0 * u
        wdt = rnd.uniform(2.2, 2.8) if lite else rnd.uniform(3.5, 4.5)
        wave, ph = rnd.uniform(0.3, 0.6), rnd.uniform(0, 6.3)
        for side in (1, -1):                             # the same lock on both sides, mirrored...
            # ...except that on screen the full version's right-hand curtain (the hoof's -X side; the
            # game turns the hoof half a turn and a little sideways) looked extra bulky, so it hangs
            # closer in (Liam, Dec 5)
            xo = x_out if (lite or side > 0) else half_w + 0.3 + (x_out - half_w - 0.3) * RIGHT_IN
            root = s0 + d1 * t_up + Vector((side * rx, 0, 0)) - w1 * rb
            p1 = Vector((side * (half_w + 0.1), root.y + 3.0, zl - 0.6))
            p2 = Vector((side * xo, (root.y + end_y) * 0.5, zl))
            p3 = Vector((side * (xo - 0.5), end_y, zl - 0.3))
            ribbon(bm, wavy(bez(root, p1, p2, p3, 10), side, wave, ph), wdt, 1.0)
    # the skirt: behind the hoof, from behind the heels and pastern down past the toe
    for i in range(SKIRT_LOCKS):
        x = -5.0 + 10.0 * i / (SKIRT_LOCKS - 1) + rnd.uniform(-0.3, 0.3)
        root = s0 + d1 * rnd.uniform(1.0, 4.0) + Vector((x * 0.8, 0, 0))
        end = Vector((x, toe_y + rnd.uniform(3.0, 7.0), -3.5 + rnd.uniform(-0.3, 0.3)))
        p1 = Vector((x * 0.9, heel_y, -3.6)); p2 = Vector((x, (heel_y + end.y) * 0.5, -3.6))
        ribbon(bm, wavy(bez(root, p1, p2, end, 10), 1, rnd.uniform(0.2, 0.4), rnd.uniform(0, 6.3)), 4.0, 1.0)
    # over the back of the pastern: lying 0.35 off the leg on the side facing the camera, down to the heels
    for i in range(0 if lite else PASTERN_LOCKS):
        x = -3.0 + 6.0 * i / (PASTERN_LOCKS - 1) + rnd.uniform(-0.2, 0.2)
        t0 = rnd.uniform(7.0, 10.0)
        path = []
        for j in range(10):
            tau = t0 * (1 - j / 9)
            b = 3.5 - 0.3 * min(1.0, tau / 7.5); a = 4.6 - 0.6 * min(1.0, tau / 7.5)
            bb = b * math.sqrt(max(0.0, 1 - (x * a / 4.6 / a) ** 2))
            path.append(s0 + d1 * tau - w1 * (bb + 0.35) + Vector((x * a / 4.6, 0, 0)))
        ribbon(bm, path, 3.5, 2.0, face=-w1)
    # the fringe: from where the pastern hair ends, flopping up over the heels' edge toward the camera
    # and just onto the top of the heels (Z 4.4), stopping short of the sole
    for i in range(FRINGE_LOCKS):
        x = -5.5 + 11.0 * i / (FRINGE_LOCKS - 1) + rnd.uniform(-0.2, 0.2)
        root = Vector((x * 0.6, heel_y - 0.6, 0.4))
        tip = Vector((x, heel_y + rnd.uniform(0.2, 0.6), 4.7 + rnd.uniform(0.0, 0.1)))
        path = bez(root, Vector((x * 0.75, heel_y - 1.6, 2.6)), Vector((x, heel_y - 0.9, 4.9)), tip, 7)
        ribbon(bm, path, 2.0, 0.8, face=Vector((0, -0.6, 0.8)).normalized())
    return bm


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


ATTACH = [("hairline", "leg"), ("heel_bulbs", "leg"), ("heel_bulbs", "hairline"), ("ergot", "leg"), ("feathers", "leg"),
          ("feathers_new", "leg"), ("feathers_lite", "leg")]


def report(parts, outline):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    tris = 0
    print("PARTS       size across (X) x along (Y) x deep (Z), cm; triangles")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        b = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        lo = Vector((min(lo.x, a.x), min(lo.y, a.y), min(lo.z, a.z)))
        hi = Vector((max(hi.x, b.x), max(hi.y, b.y), max(hi.z, b.z)))
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += t
        s = (b - a) / CM
        print(f"  {ob.name:11s} {s.x:5.1f} x {s.y:5.1f} x {s.z:5.1f}   {t:5d}")
    used = {m.name for ob in parts for m in ob.data.materials}
    print(f"TRIANGLES {tris} of {PARTS['budget']['triangles']}   MATERIALS {len(used)} {sorted(used)}")
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS      part -> attaches to: gap cm (must be 0)")
    for a, b in ATTACH:
        g = gap(by[a], by[b])
        ok &= g < 0.005
        print(f"  {a:11s} -> {b:11s} gap {g:6.3f}  {'OK' if g < 0.005 else 'FIX'}")
    # the hairline must meet the game's wall all the way round: every point of the wall's back
    # edge (the outline at Z 0) within 0.1 cm of the hairline, or inside the leg or the bulbs
    # (the notch between the heels is covered by the heel bulbs instead)
    trees = [tree(by[n])[0] for n in ("hairline", "leg", "heel_bulbs")]
    def covered(t, x):     # 0 if x is inside the part (an odd number of crossings), else the distance to it
        d, hits, q = Vector((0.31, 0.17, 0.93)).normalized(), 0, x.copy()
        for _ in range(64):
            loc = t.ray_cast(q, d)[0]
            if loc is None:
                break
            hits += 1
            q = loc + d * 1e-7
        return 0.0 if hits % 2 else t.find_nearest(x)[3]
    gaps = [(min(covered(t, Vector((p.x, p.y, 0)) * CM) for t in trees) / CM, p) for p in outline]
    worst, at = max(gaps, key=lambda g: g[0])
    good = worst < 0.1
    ok &= good
    print(f"  hairline, leg and bulbs -> the game's wall (outline at Z 0): worst gap {worst:.3f} at "
          f"({at.x:.1f}, {at.y:.1f})  {'OK' if good else 'FIX'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")
    return lo / CM, hi / CM


# ---------- preview ----------

def standin(outline):
    """A grey stand-in of the game's hoof (the wall from Z 0 to the sole's face), preview only"""
    bm = bmesh.new()
    ring = resample(outline, 96)
    loft(bm, [[(p.x, p.y, 0.0) for p in ring], [(p.x, p.y, WALL_Z) for p in ring]], cap_end=True)
    return finish(bm, "standin", material("standin", "#8a7a66", 0.9), smooth_deg=30)


def render(lo, hi, outline, coat_hex="#8b5a33"):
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
    # show the coat in a bay brown, like the game tints it
    bpy.data.materials["coat"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = srgb(coat_hex)
    st = standin(outline)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    label = bpy.data.objects.new("label", bpy.data.curves.new("label", "FONT"))
    label.data.materials.append(material("label", "#f2f2f2", 1.0))
    p = label.data.materials[0].node_tree.nodes["Principled BSDF"]
    p.inputs["Emission Color"].default_value = (1, 1, 1, 1)
    p.inputs["Emission Strength"].default_value = 0.6
    scene.collection.objects.link(label)
    label.parent = cam

    near = (Vector((-9, -16, -12)) * CM, Vector((9, 9, 6)) * CM)
    whole_front = (Vector((-13, -16, -12)) * CM, Vector((13, 14, 6)) * CM)
    whole = (lo * CM - Vector((1, 1, 1)) * CM, hi * CM + Vector((1, 1, 1)) * CM)

    def corners(bx):
        a, b = bx
        return [Vector((x, y, z)) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)]
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    game_dir = Vector((0.12, 0.22, 1)).normalized()
    S = 512
    views = [   # name, direction, up, what it fits, label, feathers shown (the Clydesdale)
        ("game", game_dir, -Y, whole_front, "the game's view, full Clydesdale feathers", True),
        ("sole", Z, -Y, near, "from the sole (+Z), heels up", False),
        ("side", X, Z, whole, "SIDE, from +X: sole to the right", False),
        ("back", -Y, Z, near, "from the heels (-Y), Clydesdale feathers", True),
        ("threeq", Vector((1, -0.6, 0.8)).normalized(), -Y, near, "three-quarter", False),
        ("threeq_back", Vector((0.9, -0.9, -0.4)).normalized(), Z, whole, "from behind, Clydesdale feathers", True),
    ]
    tiles = {}
    feathers = bpy.data.objects["feathers_new"]
    for old in ("feathers", "feathers_lite"):                # the other versions (git's preview history has them)
        bpy.data.objects[old].hide_render = True
    for name, d, up, bx, text, show_f in views:
        feathers.hide_render = not show_f
        scene.render.resolution_x = scene.render.resolution_y = S
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        pts = corners(bx)
        centre = sum(pts, Vector()) / len(pts)
        cam.matrix_world = Matrix.Translation(centre + d * 2.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        half = max(max(abs((q - centre).dot(xc)) for q in pts), max(abs((q - centre).dot(yc)) for q in pts))
        span = half * 2 * 1.05
        cam.data.ortho_scale = span
        cam.data.clip_end = 5
        label.data.body = text
        label.data.size = span * 0.045
        label.location = (-span * 0.47, span * 0.5 - label.data.size * 1.4, -0.3)
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(S, S, 4)
    rows = [[tiles["game"], tiles["sole"], tiles["threeq"]], [tiles["back"], tiles["side"], tiles["threeq_back"]]]
    sheet = np.concatenate([np.concatenate(r, 1) for r in reversed(rows)], 0)
    out = bpy.data.images.new("preview", sheet.shape[1], sheet.shape[0])
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    bpy.data.objects.remove(st)
    print("PREVIEW", OUT_PNG)


def export(parts):
    bpy.data.materials["coat"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, 1, 1, 1)
    for ob in bpy.data.objects:
        ob.select_set(ob in parts)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
parts, outline = build()
bpy.context.view_layer.update()
lo, hi = report(parts, outline)
render(lo, hi, outline)
export(parts)
