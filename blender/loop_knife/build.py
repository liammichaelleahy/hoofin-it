"""The loop knife (pick tier 1), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/loop_knife/build.py

Writes godot/models/loop_knife.glb (for the game) and blender/loop_knife/preview.png, and prints
each part's measured size in cm and the joints check (the gap between every part and the parts it
attaches to) to compare with parts.json.

Which way it faces: the origin is the middle of the loop's front cutting edge (the loop's bottom
edge, at Z = 0). The loop lies flat, its open face pointing down (-Z), so its oval is seen from
above; the neck rises from the back of the loop and the handle runs along +Y; X is across the loop.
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
OUT_GLB = os.path.join(ROOT, "godot", "models", "loop_knife.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
LOOP_W, LOOP_L = 3.0, 4.0     # the oval's outside size, across (X) and long (Y)
BAND_H, BAND_T = 1.0, 0.25    # the steel band: height (Z) and thickness
BEVEL = 0.3                   # the cutting bevel, ground on the outside of the bottom edge
NECK, NECK_H, NECK_T, RISE = 3.5, 0.9, 0.5, 1.1
NECK_T1 = 0.6                 # the neck widens to this where it enters the handle
HANDLE = 11.5
TALL0, TALL1 = 2.2, 2.8       # the oval section, front and back
WIDE0, WIDE1 = 1.7, 2.0
CURVE = 0.5                   # the banana curve: the middle bows up this much
BUTT = 1.0                    # the rounded end
SLOT_W, SLOT_D = 0.35, 0.3    # the slot along the underside (the tang is 0.3 wide in it)
TANG, TANG_W = 8.5, 0.3
RIVET_D, DOME = 0.7, 0.08     # a low smooth dome (blender/CLAUDE.md)
RIVET_SIDES = 16
RIVETS_AT = (2.5, 5.5)        # from the handle's front end
OVAL = 18                     # points round the handle's oval (plus 2 for the slot)
CHAMFER = 0.2                 # the rounded edge round the handle's flat front end
TANG_SUNK = 0.05              # the tang sits this far up inside its slot, so the slot shows
SINK = 0.05                   # how far joints overlap, so parts touch (under the 1 mm the check allows)

# where things go along Y (the origin is the front of the cutting edge, on the band's inside)
LOOP_FRONT = -BAND_T                      # the outside of the band at the front
LOOP_BACK = LOOP_FRONT + LOOP_L
H0 = LOOP_BACK + NECK                     # the handle's front end
H1 = H0 + HANDLE                          # the end of the butt
NECK_Z0 = BAND_H / 2                      # the neck's centre line where it leaves the loop
NECK_Z1 = NECK_Z0 + RISE                  # ... and where it meets the handle
ZC0 = NECK_Z1 - NECK_H / 2 + TALL0 / 2    # the handle's centre line at its front, so the neck's
                                          # bottom lines up with the slot along the underside
TANG_GAP = 0.4                            # the tang stops this far short of the front face
TANG_END = H0 + TANG_GAP + TANG

# ---------- helpers ----------


def srgb(hex_):
    """'#b3261e' -> a linear colour for Blender"""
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


def finish(bm, name, mat):
    """Turn a bmesh into a smooth-shaded object with one material"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(50))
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


def cap(bm, ring, centre):
    """Close a ring with a fan of triangles to one centre point (in cm)"""
    c = bm.verts.new(v(*centre))
    for k in range(len(ring)):
        bm.faces.new([ring[k], ring[(k + 1) % len(ring)], c])


def lathe_into(bm, profile, centre, axis, sides=8):
    """Spin a profile [(along, radius), ...] (cm) around a line through centre along axis"""
    axis = Vector(axis).normalized()
    u = axis.orthogonal().normalized()
    w = axis.cross(u)
    rings, tips = [], []
    for along, r in profile:
        c = Vector(centre) + axis * along
        if r == 0:
            tips.append((len(rings), bm.verts.new(c * CM)))
            rings.append(None)
            continue
        rings.append([bm.verts.new((c + (u * math.cos(a) + w * math.sin(a)) * r) * CM)
                      for a in (2 * math.pi * k / sides for k in range(sides))])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        if a is None or b is None:
            ring = b if a is None else a
            tip = dict(tips)[i if a is None else i + 1]
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])
        else:
            bridge(bm, [a, b])


def sweep_box(name, path, rx, rn, mat):
    """A flat bar along a path in the Y-Z plane: rx = half its thickness across X (one number, or
    one per path point), rn = half its height"""
    rxs = rx if isinstance(rx, list) else [rx] * len(path)
    bm = bmesh.new()
    side = Vector((1, 0, 0))
    rings = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = t.cross(side).normalized()
        if n.z < 0:
            n = -n
        rings.append([bm.verts.new((p + side * sx * rxs[i] + n * sn * rn) * CM)
                      for sx, sn in ((1, -1), (1, 1), (-1, 1), (-1, -1))])
    bridge(bm, rings)
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    return finish(bm, name, mat)


# ---------- the handle's shape ----------


def handle_section(y):
    """The handle at y: (centre height, half width, half height, scale) in cm"""
    u = (y - H0) / HANDLE
    zc = ZC0 + CURVE * math.sin(math.pi * min(max(u, 0), 1))
    t = min(max((y - H0) / (HANDLE - BUTT), 0), 1)
    e = math.sin(t * math.pi / 2)            # swells toward the back
    a = (WIDE0 + (WIDE1 - WIDE0) * e) / 2
    b = (TALL0 + (TALL1 - TALL0) * e) / 2
    scale = 1.0
    if y > H1 - BUTT:                         # the rounded butt
        s = min((y - (H1 - BUTT)) / BUTT, 1)
        scale = math.cos(math.asin(s))
    return zc, a, b, scale


def slot_floor(y):
    """Height of the handle's underside at the slot's edge (where the tang's bottom sits)"""
    zc, a, b, _ = handle_section(y)
    s = SLOT_W / 2
    return zc - b * math.sqrt(1 - (s / a) ** 2)


# ---------- the parts ----------


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", "#c9ccd1", 0.32, 0.35)
    wood = material("wood", "#9b5b34", 0.7)
    brass = material("brass", "#c8a046", 0.3, 0.35)

    # loop: a band standing on edge, bent into a closed oval; the bottom edge is ground on the
    # outside down to a sharp line on the inside face
    A, B = LOOP_W / 2, LOOP_L / 2
    cy = LOOP_FRONT + B
    bm = bmesh.new()
    rings = []
    for k in range(32):
        th = -math.pi / 2 + 2 * math.pi * k / 32
        p = Vector((A * math.cos(th), cy + B * math.sin(th), 0))
        n = Vector((math.cos(th) / A, math.sin(th) / B, 0)).normalized()
        q = p - n * BAND_T
        rings.append([bm.verts.new(v(q.x, q.y, 0)), bm.verts.new(v(p.x, p.y, BEVEL)),
                      bm.verts.new(v(p.x, p.y, BAND_H)), bm.verts.new(v(q.x, q.y, BAND_H))])
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for j in range(4):
            bm.faces.new([a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]])
    loop = finish(bm, "loop", steel)

    # neck: a flat bar on edge from the back of the loop, rising to the handle's front end
    path, rxs = [], []
    for i in range(11):
        t = i / 10
        s = t * t * (3 - 2 * t)                 # an S-bend: level at both ends
        path.append(Vector((0, LOOP_BACK - SINK + (NECK + 2 * SINK) * t, NECK_Z0 + RISE * s)))
        w = max(0.0, (t - 0.6) / 0.4)           # widens over the last 40%, like the tang carried on
        rxs.append((NECK_T + (NECK_T1 - NECK_T) * w * w * (3 - 2 * w)) / 2)
    neck = sweep_box("neck", path, rxs, NECK_H / 2, steel)

    # handle: oval sections along Y, with a notch in the underside for the tang's slot
    # the front end: a rounded chamfer (a quarter circle), then the body
    front = [(H0 + CHAMFER * (1 - math.cos(math.radians(f))), CHAMFER * (1 - math.sin(math.radians(f))))
             for f in (0, 30, 60)]
    ys = [H0 + CHAMFER + (HANDLE - BUTT - CHAMFER) * i / 6 for i in range(7)]
    ys += [TANG_END, TANG_END + 0.1]
    ys += [H1 - BUTT + BUTT * math.sin(math.radians(90 * k / 5)) for k in range(1, 5)]
    ys = sorted(set(round(y, 4) for y in ys))
    bm = bmesh.new()
    rings = []
    for y, inset in front + [(y, 0.0) for y in ys]:
        zc, a, b, sc = handle_section(y)
        a, b = a * sc - inset, b * sc - inset
        s = SLOT_W / 2 * sc
        d = SLOT_D if y <= TANG_END + 1e-4 else 0.004
        th0 = -math.acos(s / a)
        th1 = math.acos(s / a) - math.pi + 2 * math.pi
        ring = [bm.verts.new(v(a * math.cos(th), y, zc + b * math.sin(th)))
                for th in (th0 + (th1 - th0) * k / (OVAL - 1) for k in range(OVAL))]
        zb = zc - b * math.sqrt(1 - (s / a) ** 2)
        ring += [bm.verts.new(v(-s, y, zb + d)), bm.verts.new(v(s, y, zb + d))]
        rings.append(ring)
    bridge(bm, rings)
    zc, _, _, _ = handle_section(H0)
    cap(bm, list(reversed(rings[0])), (0, H0, zc))
    zc, _, _, _ = handle_section(H1)
    cap(bm, rings[-1], (0, H1, zc))
    handle = finish(bm, "handle", wood)

    # tang: the steel strip in the slot, its bottom 0.05 up inside it, its top on the slot's roof
    path = []
    for i in range(9):
        y = H0 + TANG_GAP + TANG * i / 8
        path.append(Vector((0, y, slot_floor(y) + TANG_SUNK + (SLOT_D - TANG_SUNK + 0.01) / 2)))
    tang = sweep_box("tang", path, TANG_W / 2, (SLOT_D - TANG_SUNK + 0.01) / 2, steel)

    # rivets: a domed head on each side of the handle, sunk a hair into the wood
    bm = bmesh.new()
    r = RIVET_D / 2
    for at in RIVETS_AT:
        y = H0 + at
        zc, a, b, _ = handle_section(y)
        for sx in (1, -1):
            base = Vector((sx * (a - SINK), y, zc))
            lathe_into(bm, [(0, 0), (0, r), (SINK + DOME, 0)], base, (sx, 0, 0), RIVET_SIDES)
    rivets = finish(bm, "rivets", brass)

    return [loop, neck, handle, tang, rivets]


# ---------- checks ----------


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART        length(Y)  across(X)  height(Z)   cm   triangles")
    for ob in parts:
        vs = [v.co for v in ob.data.vertices]
        a = Vector([min(v[i] for v in vs) for i in range(3)])
        b = Vector([max(v[i] for v in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s = (b - a) / CM
        print(f"{ob.name:10s}  {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {n:6d}"
              f"   y {a.y / CM:6.2f} .. {b.y / CM:6.2f}   z {a.z / CM:5.2f} .. {b.z / CM:5.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE       {s.y:8.2f}  {s.x:9.2f}  {s.z:9.2f}        {tris:6d}  (budget {PARTS['budget']['triangles']})")
    print(f"BOUNDS cm   min {tuple(round(x / CM, 2) for x in lo)}  max {tuple(round(x / CM, 2) for x in hi)}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def islands(ob):
    """The separate pieces of a part (the rivets are four heads), as lists of polygons"""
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


def tree(ob, polys=None):
    vs = [x.co.copy() for x in ob.data.vertices]
    polys = polys or [p.vertices[:] for p in ob.data.polygons]
    return BVHTree.FromPolygons(vs, polys), [vs[i] for i in {i for p in polys for i in p}]


def gap(ta, va, tb, vb):
    """(gap, deepest overlap) between two meshes, in cm. Gap 0 means they touch or cross."""
    g = 0.0 if ta.overlap(tb) else min(min(tb.find_nearest(x)[3] for x in va),
                                       min(ta.find_nearest(x)[3] for x in vb))
    deep = 0.0
    for t, pts in ((tb, va), (ta, vb)):
        for x in pts:
            if inside(t, x):
                deep = max(deep, t.find_nearest(x)[3])
    return g / CM, deep / CM


def inside(t, x):
    """Is point x inside the closed mesh t? Count how many times a ray from it crosses the surface."""
    d = Vector((0.31, 0.17, 0.93)).normalized()     # an odd direction, so it doesn't run along edges
    hits, p = 0, x.copy()
    for _ in range(64):
        loc, _, _, _ = t.ray_cast(p, d)
        if loc is None:
            break
        hits += 1
        p = loc + d * 1e-6
    return hits % 2 == 1


def joints(parts):
    """Every part against every part its attaches_to names; each separate piece must touch too"""
    by = {ob.name: ob for ob in parts}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"\b{n}\b", spec["attaches_to"])]
        ta, va = tree(ob)
        for n in targets:
            tb, vb = tree(by[n])
            g, d = gap(ta, va, tb, vb)
            good = g < 0.005 and d < 0.1
            ok &= good
            print(f"  {ob.name:8s} -> {n:8s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}")
        pieces = islands(ob)
        if len(pieces) > 1:
            for i, polys in enumerate(pieces):
                tp, vp = tree(ob, polys)
                best = min(gap(tp, vp, *tree(by[n]))[0] for n in targets)
                good = best < 0.005
                ok &= good
                print(f"  {ob.name:8s} piece {i + 1}: nearest gap {best:6.3f}  {'OK' if good else 'FLOATING'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def render(lo, hi):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("RENDER ENGINE", scene.render.engine)
    R = 512
    scene.render.resolution_x = scene.render.resolution_y = R
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)   # a dark blue-grey, so steel and wood both stand out
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    for rot, energy in (((50, 10, 35), 3.0), ((-120, 0, -30), 1.2)):   # a key light and a fill from below
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(sun)

    center = (lo + hi) / 2
    corners = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    Z, Y = Vector((0, 0, 1)), Vector((0, 1, 0))
    views = [   # (camera direction from the centre, which way is up on screen)
        ("front", Vector((0, -1, 0)), Z),
        ("side", Vector((1, 0, 0)), Z),
        ("top", Vector((0, 0, 1)), Y),
        ("threeq", Vector((1, -0.8, 0.7)).normalized(), Z),
        ("bottom", Vector((0, 0, -1)), Y),
        ("threeq_below", Vector((-1, -0.9, -0.6)).normalized(), Z),
    ]
    tiles = []
    for name, d, up in views:
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        cam.matrix_world = Matrix.Translation(center + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        fit = max(max(abs((c - center).dot(xc)), abs((c - center).dot(yc))) for c in corners) * 2
        cam.data.ortho_scale = fit * 1.12
        cam.data.clip_end = 5
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles.append(np.array(img.pixels[:]).reshape(R, R, 4))
    # a 3x2 sheet: front, side, top on top; three-quarter, bottom, three-quarter from below underneath
    # (Blender's image rows go bottom up)
    sheet = np.concatenate([np.concatenate(tiles[3:], 1), np.concatenate(tiles[:3], 1)], 0)
    out = bpy.data.images.new("preview", 3 * R, 2 * R)
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG)


def export(parts):
    for ob in bpy.data.objects:
        ob.select_set(ob in parts)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


parts = build()
lo, hi = report(parts)
joints(parts)
export(parts)
render(lo, hi)
