"""Cow lower leg for Hoofin' It: hairline round both claws, the cleft between them, dewclaws and the
leg (pastern, fetlock and cannon in one tube) (parts.json, OK'd by Liam on Dec 5, with a white leg).
Made from the goat leg's script (blender/goat_leg/build.py, approved Dec 5) with a cow's proportions:
a leg narrower than the hoof, a shorter pastern, bigger dark dewclaws higher up, a shaggier hairline.
The heel bulbs are in each claw's sole (hoof.gd heel), not here.

Run from the project folder:
    Blender -b --factory-startup --python blender/cow_leg/build.py
Writes godot/models/cow_leg.glb (for the game) and blender/cow_leg/preview.png (the game's view,
the sole view, side, back and three-quarter, each with a grey stand-in of the game's two claws), and
prints each part's size in cm, its triangles and the gap at every joint.

Which way it faces: the same as the horse leg (blender/horse_leg/build.py). The hoof's own space
(hoof.gd), in cm: X across, +Y toward the toes, +Z out of the sole toward the camera. The origin is
the middle of the hoof outline on the plane where the wall meets the hairline (z = 0); the wall runs
from there to Z 4.4, the sole's face. The heels are at -Y, and the leg leaves from there going -Y and -Z.

The claw outlines are read from hoof.gd (CLAWS, the pointed look B that Liam chose), so the hairline
follows the walls exactly.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "cow_leg.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
HOOF_GD = os.path.join(ROOT, "godot", "scripts", "hoof.gd")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01

UNIT_CM = 16.0
PX = 0.95 / 300.0 * UNIT_CM    # cm per drawing pixel
WALL_Z = (0.26 + 0.016) * UNIT_CM
CLAW_LOOK = 1                  # hoof.gd CLAWS[1], B pointed

# ---------- the sizes (parts.json, cm) ----------
SIDES = 20
HAIR_R, HAIR_Z = 0.4, -0.15            # the hairline roll: 0.8 wide; how far back its middle sits
HAIR_SHAG = 0.4                        # how far its edge wavers outward over the heels, in about 7 tufts (the photos' uneven hair; 0.2 couldn't be seen)
HAIR_OUT_HEELS, HAIR_OUT_TOE = 0.05, -0.25
HAIR_SAMPLES, HAIR_SIDES = 36, 6
PASTERN_TILT, FETLOCK_BEND = 40.0, 35.0
PASTERN_LEN = 9.0
PASTERN_BOT, PASTERN_TOP = (8.0, 6.6), (7.0, 6.0)    # narrower than the list's 9.0 (critic: the photos show about 0.6 of the hoof)
FETLOCK_W, FETLOCK_D, FETLOCK_BACK = 8.2, 7.6, 0.8
CANNON_LEN, CANNON_W, CANNON_D = 26.0, 7.0, 6.2
DEW_UP, DEW_ANGLE = 6.6, 58.0          # dewclaws: how far up the leg from where the pastern starts (about 7 from the heels); how far round from the middle of the back toward the sides (degrees), so they sit near the leg's outline, not like a pair of eyes (critic)
DEW_W, DEW_L, DEW_H = 1.8, 3.2, 1.2    # each a pointed cone: wide, long, how far it stands proud; its tip points down the leg
CLEFT_HEEL_Z, CLEFT_TOE_Z = 1.0, -0.2  # the cleft skin's face: up into the gap at the heels, back at the toes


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


def loft(bm, rings, cap_start=False, cap_end=False):
    """Join rings of points (cm) with quads, uvs round (u) and along (v, cm / 10) for the hair texture"""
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
    """A ring round c across direction t: a half across (X), b half deep (toward the toe side)"""
    t = Vector(t).normalized()
    w = Vector((1, 0, 0)).cross(t).normalized()
    return [tuple(Vector(c) + a * math.cos(q) * Vector((1, 0, 0)) + b * math.sin(q) * w)
            for q in (2 * math.pi * k / sides for k in range(sides))]


def ellipsoid(bm, c, r, segs=14, rings=8, axes=None):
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


# ---------- the game's claws ----------

def bezier_pts(cmds, steps=24):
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
    return pts


def claw_outlines():
    """hoof.gd's two claws (right, then its mirror on the left), in cm in the hoof's space (toes at +Y)"""
    src = open(HOOF_GD, encoding="utf-8").read()
    body = re.search(r"const CLAWS := \[\n(.*?)\n\]", src, re.S).group(1)
    looks = [json.loads(line.strip().rstrip(",")) for line in body.split("\n") if line.strip()]
    right = bezier_pts(looks[CLAW_LOOK])
    out = []
    for side in (1, -1):
        pts = [Vector(((p.x - 150) * side * PX, -(p.y - 150) * PX)) for p in right]
        if side < 0:
            pts.reverse()      # keep both loops going the same way round
        out.append(pts)
    return out


def area(poly):
    return 0.5 * sum(a.x * b.y - b.x * a.y for a, b in zip(poly, poly[1:] + poly[:1]))


def hull(pts):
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
    seg = [(a - b).length for a, b in zip(poly, poly[1:] + poly[:1])]
    total, out, k, run = sum(seg), [], 0, 0.0
    for i in range(n):
        want = total * i / n
        while run + seg[k] < want:
            run += seg[k]; k += 1
        a, b = poly[k], poly[(k + 1) % len(poly)]
        out.append(a.lerp(b, (want - run) / seg[k]))
    return out


def inner_x(claw, y):
    """The right claw's inner wall (toward the gap) at height y: the smallest x of its outline there"""
    best = None
    for a, b in zip(claw, claw[1:] + claw[:1]):
        if (a.y - y) * (b.y - y) <= 0 and a.y != b.y:
            x = a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y)
            best = x if best is None else min(best, x)
    return best


# ---------- the parts ----------

def build():
    coat = material("coat", "#ffffff", 0.95)
    horn = material("dewclaw_horn", "#4a4038", 0.55)      # dark grey-brown, like the photos
    dark = material("cleft_skin", "#3d3a3a", 0.75)
    claws = claw_outlines()
    both = claws[0] + claws[1]
    hl = hull(both)
    heel_y = min(p.y for p in both)
    toe_y = max(p.y for p in both)
    parts = []

    tp = math.radians(PASTERN_TILT)
    d1 = Vector((0, -math.cos(tp), -math.sin(tp)))
    tc = math.radians(PASTERN_TILT - FETLOCK_BEND)
    d2 = Vector((0, -math.cos(tc), -math.sin(tc)))
    dm = (d1 + d2).normalized()
    s0 = Vector((0, heel_y + 2.0, -2.4))       # the pastern proper starts just behind the heels
    fet = s0 + d1 * PASTERN_LEN
    w1 = Vector((1, 0, 0)).cross(d1).normalized()      # the leg's front (toe side); -w1 is its back, toward the camera
    wm = Vector((1, 0, 0)).cross(dm).normalized()
    w2 = Vector((1, 0, 0)).cross(d2).normalized()

    def pastern_at(t):          # half across and half deep, t cm up the pastern from s0
        k = min(1.0, t / (PASTERN_LEN - 2.5))
        return (PASTERN_BOT[0] + (PASTERN_TOP[0] - PASTERN_BOT[0]) * k) / 2, (PASTERN_BOT[1] + (PASTERN_TOP[1] - PASTERN_BOT[1]) * k) / 2

    # the leg: one smooth tube from just behind the claws, up the pastern, through the fetlock
    # (bulging toward the back) and the cannon, open off the top of the screen
    rings = [
        [(p.x, p.y, -0.3) for p in polar(hl, SIDES, 0.15)],
        [(p.x, p.y, -1.4) for p in polar([q * 0.9 for q in hl], SIDES, 0.0, Vector((0, -1.0)))],
        ellipse(s0, d1, *pastern_at(0)),
        ellipse(s0 + d1 * 3.5, d1, *pastern_at(3.5)),
        ellipse(s0 + d1 * 6.0, d1, *pastern_at(6.0)),
        ellipse(fet - d1 * 1.6, d1, 3.75, 3.35),
        ellipse(fet - wm * FETLOCK_BACK * 0.5, dm, FETLOCK_W / 2, FETLOCK_D / 2),
        ellipse(fet + d2 * 2.0 - w2 * 0.2, d2, 3.85, 3.45),
        ellipse(fet + d2 * 3.6, d2, 3.6, 3.2),
        ellipse(fet + d2 * 4.5, d2, CANNON_W / 2, CANNON_D / 2),
        ellipse(fet + d2 * 15.0, d2, CANNON_W / 2 * 0.97, CANNON_D / 2 * 0.97),
        ellipse(fet + d2 * CANNON_LEN, d2, CANNON_W / 2 * 0.94, CANNON_D / 2 * 0.94),
    ]
    bm = bmesh.new()
    loft(bm, rings, cap_start=True)
    parts.append(finish(bm, "leg", coat))

    # hairline: a soft roll round each claw, just over the wall's back edge at the heels and tucked
    # inside it toward the toes; along the inner walls it runs down into the gap
    bm = bmesh.new()
    for claw in claws:
        ring = resample(claw, HAIR_SAMPLES)
        turn = 1 if area(ring) > 0 else -1          # outward = right of the direction of travel when anticlockwise
        rings = []
        for i, p in enumerate(ring):
            tg = (ring[(i + 1) % len(ring)] - ring[i - 1]).normalized()
            out = Vector((tg.y, -tg.x)) * turn
            k = min(1.0, max(0.0, (p.y - (heel_y + 3.0)) / 2.0))
            off = HAIR_OUT_HEELS + (HAIR_OUT_TOE - HAIR_OUT_HEELS) * k
            t = i / len(ring)        # shaggy: tufts hang out a little further here and there over the heels
            off += HAIR_SHAG * (1 - k) * max(0.0, 0.6 * math.sin(2 * math.pi * 7 * t) + 0.4 * math.sin(2 * math.pi * 12 * t + 1.3))
            o3 = Vector((out.x, out.y, 0))
            c = Vector((p.x, p.y, HAIR_Z)) + o3 * off
            rings.append([tuple(c + HAIR_R * math.cos(q) * o3 + Vector((0, 0, 0.6 * math.sin(q))))
                          for q in (2 * math.pi * k2 / HAIR_SIDES for k2 in range(HAIR_SIDES))])
        loft(bm, rings + rings[:1])
    parts.append(finish(bm, "hairline", coat))

    # the cleft: skin filling the gap between the claws, its face up in the gap at the heels and
    # dropping back toward the toes, a little wider than the gap so it tucks under both walls
    bm = bmesh.new()
    n = 14
    secs = []
    for i in range(n + 1):
        y = heel_y + 0.3 + (toe_y - 1.0 - heel_y - 0.3) * i / n
        g = (inner_x(claws[0], y) or 0.3) + 0.15
        zf = CLEFT_HEEL_Z + (CLEFT_TOE_Z - CLEFT_HEEL_Z) * min(1.0, i / (n * 0.5))
        secs.append([(-g, y, -0.6), (g, y, -0.6), (g, y, zf - 0.15), (g * 0.4, y, zf), (-g * 0.4, y, zf), (-g, y, zf - 0.15)])
    loft(bm, secs, cap_start=True, cap_end=True)
    parts.append(finish(bm, "cleft", dark, smooth_deg=50))
    # (the heel bulbs are part of each claw's sole now, drawn by the game like the horse's frog:
    # hoof.gd heel. Liam, Dec 5: the pads stuck on here looked unnatural)

    # dewclaws: two blunt horn cones on the back of the leg (the side facing the camera), out toward
    # its sides, their tips pointing down the leg toward the heels
    bm = bmesh.new()
    a, b = pastern_at(DEW_UP)
    for s in (1, -1):
        th = math.radians(DEW_ANGLE) * s
        base = s0 + d1 * DEW_UP + Vector((a * math.sin(th), 0, 0)) - w1 * (b * math.cos(th))
        nrm = (Vector((math.sin(th) / a, 0, 0)) - w1 * (math.cos(th) / b)).normalized()   # the tube's outward normal there
        side = d1.cross(nrm).normalized()
        along = nrm.cross(side).normalized()
        down = -along
        cone = [(-0.3, 1.0, 0.0), (0.35, 0.8, 0.3), (0.75, 0.45, 0.7), (1.0, 0.0, 1.1)]   # (how far out / DEW_H, size, how far down / DEW_L)
        rings = [[tuple(base + nrm * (h * DEW_H) + down * (dn * DEW_L * 0.5)
                        + sz * (DEW_W / 2 * math.cos(q) * side + DEW_L / 2 * math.sin(q) * along))
                  for q in (2 * math.pi * k / 12 for k in range(12))] for h, sz, dn in cone[:-1]]
        loft(bm, rings, cap_start=True)
        tip = bm.verts.new((base + nrm * DEW_H + down * (1.1 * DEW_L * 0.5)) * CM)
        last = list(bm.verts)[-13:-1]
        for k in range(12):
            bm.faces.new([last[k], last[(k + 1) % 12], tip])
    parts.append(finish(bm, "dewclaws", horn))
    return parts, claws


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


ATTACH = [("hairline", "leg"), ("cleft", "leg"), ("cleft", "hairline"),
          ("dewclaws", "leg")]


def report(parts, claws):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    tris = 0
    print("PARTS        size across (X) x along (Y) x deep (Z), cm; triangles")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        b = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        lo = Vector((min(lo.x, a.x), min(lo.y, a.y), min(lo.z, a.z)))
        hi = Vector((max(hi.x, b.x), max(hi.y, b.y), max(hi.z, b.z)))
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += t
        s = (b - a) / CM
        print(f"  {ob.name:12s} {s.x:5.1f} x {s.y:5.1f} x {s.z:5.1f}   {t:5d}")
    used = {m.name for ob in parts for m in ob.data.materials}
    print(f"TRIANGLES {tris} of {PARTS['budget']['triangles']}   MATERIALS {len(used)} {sorted(used)}")
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS       part -> attaches to: gap cm (must be 0)")
    for a, b in ATTACH:
        g = gap(by[a], by[b])
        ok &= g < 0.005
        print(f"  {a:12s} -> {b:12s} gap {g:6.3f}  {'OK' if g < 0.005 else 'FIX'}")
    trees = [tree(by[n])[0] for n in ("hairline", "leg", "cleft")]

    def covered(t, x):
        d, hits, q = Vector((0.31, 0.17, 0.93)).normalized(), 0, x.copy()
        for _ in range(64):
            loc = t.ray_cast(q, d)[0]
            if loc is None:
                break
            hits += 1
            q = loc + d * 1e-7
        return 0.0 if hits % 2 else t.find_nearest(x)[3]
    gaps = [(min(covered(t, Vector((p.x, p.y, 0)) * CM) for t in trees) / CM, p) for claw in claws for p in claw]
    worst, at = max(gaps, key=lambda g: g[0])
    good = worst < 0.1
    ok &= good
    print(f"  hairline, leg, bulbs and cleft -> the game's walls (outlines at Z 0): worst gap {worst:.3f} at "
          f"({at.x:.1f}, {at.y:.1f})  {'OK' if good else 'FIX'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")
    return lo / CM, hi / CM


# ---------- preview ----------

def standin(claws):
    """A grey stand-in of the game's two claws (walls from Z 0 to the sole's face), preview only"""
    bm = bmesh.new()
    for claw in claws:
        ring = resample(claw, 96)
        loft(bm, [[(p.x, p.y, 0.0) for p in ring], [(p.x, p.y, WALL_Z) for p in ring]], cap_end=True)
    return finish(bm, "standin", material("standin", "#8f8a84", 0.9), smooth_deg=30)


def render(lo, hi, claws, coat_hex="#ebe7df"):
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
    bpy.data.materials["coat"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = srgb(coat_hex)
    st = standin(claws)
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
    whole = (lo * CM - Vector((1, 1, 1)) * CM, hi * CM + Vector((1, 1, 1)) * CM)

    def corners(bx):
        a, b = bx
        return [Vector((x, y, z)) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)]
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    game_dir = Vector((0.12, 0.22, 1)).normalized()
    S = 512
    views = [
        ("game", game_dir, -Y, near, "the game's view (heels up)"),
        ("sole", Z, -Y, near, "from the sole (+Z), heels up"),
        ("side", X, Z, whole, "SIDE, from +X: sole to the right"),
        ("back", -Y, Z, near, "from the heels (-Y)"),
        ("threeq", Vector((1, -0.6, 0.8)).normalized(), -Y, near, "three-quarter"),
        ("threeq_back", Vector((0.9, -0.9, -0.4)).normalized(), Z, whole, "from behind"),
    ]
    tiles = {}
    for name, d, up, bx, text in views:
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
parts, claws = build()
bpy.context.view_layer.update()
lo, hi = report(parts, claws)
render(lo, hi, claws)
export(parts)
